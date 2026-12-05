# Informe de estabilización de juego e interfaz — Fase B

**Fecha:** 4 de diciembre de 2026
**Rama local:** `codex/phase-b-movement-fix`
**Estado:** cambios locales sin commit, merge ni push

## Alcance y autoridad

Se estabilizaron el controlador de Patchesse, la gestión central de entradas,
el HUD, los menús, los botones, la terminal virtual, el panel de telemetría y
su integración con el API Python. La escena continúa llamando al motor
científico existente mediante el API. No se inició la Fase C ni se modificó
ERS-001 v0.6. El archivo ERS no existe en el checkout; las decisiones de
jugabilidad y esta matriz son propuestas de la implementación Phase B, no una
aprobación o reinterpretación de la ERS.

## Causas raíz y correcciones

| Hallazgo | Causa | Corrección |
|---|---|---|
| Escape no cerraba una terminal enfocada | El cierre estaba en `_unhandled_input`; un `LineEdit` podía marcar Escape como manejado antes de que el coordinador lo viera. | El coordinador maneja Escape en `_input`, antes del control GUI, priorizando cerrar la interfaz activa. |
| Escape de reasignación también cerraba el menú | InputManager cancelaba la captura, pero MissionControl recibía el mismo evento y lo interpretaba como acción de menú. | InputManager expone una supresión de un solo evento que permite cancelar la captura sin cerrar la vista de controles. |
| Error de GDScript al comprobar foco | `is_text_entry_focused()` guardaba el foco como `Control`, pero el recorrido del árbol podía alcanzar un padre como `CanvasLayer`. | El recorrido usa `Node`, devuelve al encontrar `LineEdit`/`TextEdit` y deja de fallar ante otros tipos de padre. |
| El HUD no dibujaba sus valores de estado | Se asignó `OVERRUN_TRIM_ELLIPSIS` a `Label` sin activar el modo de recorte asociado; Godot mantenía el texto actualizado pero lo omitía en pantalla. | Se retiró esa configuración de los labels del HUD. La inspección con un API limpio muestra tiempo, pausa, escala, eventos y estado de misión. |
| Las acciones del menú perdían nombres al reconstruir vistas | `_build_view()` marcaba los hijos `queue_free()` y agregaba reemplazos con nombres iguales antes de que los anteriores salieran del árbol. | Los nodos se remueven del contenedor antes de `queue_free()`; los nombres estables y las referencias dinámicas se conservan. |
| Estado de Reset dependía del orden de creación | El menú consultaba el estado de sesión antes de crear el botón Reset; el cambio de sesión podía no alcanzar el botón de la vista recién reconstruida. | El estado se aplica después de construir todas las acciones; Reset queda bloqueado sin sesión y habilitado con sesión. |
| HUD desbordado a resolución predeterminada | Acciones de tiempo y navegación compartían una sola fila; el tamaño inicial era mayor que pantallas comunes. | Controles temporales y navegación están separados en dos filas; estado y detalle temporal usan filas compactas; default 960×640; guía inferior en tres líneas. |
| SpinBox mostraba el mínimo antes de conexión | El valor predeterminado de `SpinBox` era 0.01 aunque el preset inicial es 1x. | El valor visible inicial ahora es 1.0x. |
| Terminal dependía de ayuda estática | La UI no tenía una referencia ligada al registro ejecutable. | El API expone el catálogo Python; la terminal busca sus metadatos y valida el texto que el jugador escribe. En la siguiente iteración se retiró Tab/autocomplete e inserción para conservar la entrada manual. |
| 10000x no estaba aceptado por API | El límite del adaptador era 1000 pese al requisito de aceleración 10000x. | Límite alineado a 10000; Python conserva la autoridad de escala y tiempos programados. |
| Instrucción anterior de prueba usaba ruta relativa desde carpeta incorrecta | `client/godot` solo existe relativo a la raíz del repositorio; PowerShell se inició en `C:\Users\patch`. | README y checklist ahora indican iniciar en raíz o usar la ruta absoluta. |

La prueba de UI también detectó un acceso de test incorrecto: varios botones
se buscaron como hijos directos del HUD aunque están en contenedores internos.
La prueba usa búsqueda recursiva o referencias de acciones y ahora verifica
efectos, no solo existencia.

## Tabla definitiva de controles

| Acción | Tecla por defecto |
|---|---|
| Mover arriba / abajo / izquierda / derecha | W / S / A / D y flechas |
| Correr | Left Shift |
| Agacharse | Left Ctrl |
| Salto visual | Space |
| Interactuar | E, solo a proximidad |
| Menú / cerrar panel activo | Escape |
| Ayuda / misión / telemetría / terminal | F1 / F2 / F3 / F4 |
| Pausa científica | P |

Reasignación y restauración se gestionan desde el menú y se guardan en
`user://settings.cfg`. La guía del juego refleja los bindings activos.

## Implementación y botones

`PatchessePlayer` usa `CharacterBody2D`, velocidades exportadas de 145/235/78
px/s, `Input.get_vector()`, normalización diagonal, `velocity` y
`move_and_slide()`. Salto solo cambia la ilustración. Las colisiones del piso,
paredes y estaciones siguen activas. Escape cierra terminal/telemetría incluso
cuando la entrada de texto tiene foco. La pausa Python no pausa el `SceneTree`;
abrir el menú tampoco llama al API científico.

El inventario de señales, funciones, dependencias, estados de habilitación y
resultados automatizados está en
[`docs/verification/ui-functional-matrix.md`](../verification/ui-functional-matrix.md).
La guía de comportamiento y prioridades está en
[`docs/gameplay/controls.md`](../gameplay/controls.md) y
[`docs/gameplay/player-controller.md`](../gameplay/player-controller.md).

## Verificación realmente ejecutada

Entorno: Windows, Godot 4.7.2 estable (`C:\Tools\Godot\`), Python 3.13 del
`.venv`; las pruebas HTTP locales usan loopback.

| Comprobación | Resultado |
|---|---|
| `Godot --headless --path client/godot --editor --quit` | Código de salida 0; registró clases e importó `en.csv`. Emitió un aviso `Safe save failed` al guardar preferencias del editor en el entorno aislado; no hubo errores de carga/sintaxis. |
| `Godot --headless --path client/godot --quit-after 8` | Código de salida 0 al iniciar y cerrar la escena principal. |
| `movement_smoke_test.gd` | PASS: WASD, flechas, cambio real de posición, diagonal, caminar/correr/agacharse, salto y retorno, paredes, estación, recuperación de UI, reloj pausado y API Python. |
| `phase_b_functional_test.gd` | PASS en la estabilización previa: botones, menú/ajustes, foco, atajos, pausas, catálogo/validación, telemetría y reset. La iteración posterior valida búsqueda, escritura manual, sin autofill y replay tutorial con misión 1/8. |
| Revisión gráfica de arranque | Observada en Godot 4.7.2 con API nueva en puerto aislado: HUD a 960×640, estados en pantalla, estaciones y guía visibles. Connect mostró `API connected`, `Paused`, `0.000 s`, `×1`, cero eventos y `nominal`; menú y misión mostraron datos live. Movimiento continuo y accesibilidad siguen pendientes de revisión manual. |
| `ruff format --check src tests` | 44 archivos ya formateados. |
| `ruff check src tests` | Todos los controles pasan. |
| `mypy src` | Sin errores en 31 archivos. |
| `pytest -v` | **85 passed en 5.01 s**, Phase A/B. |
| `pip check` | Sin dependencias rotas. |
| CLI `python -m patch_beyond` | Resultado Phase A documentado: ida 1.0 s, respuesta 2.25 s, tres eventos. El motor científico de Phase A no se modificó en esta estabilización. |

Las comprobaciones headless, integración y la observación visual inicial son
distintas de la lista pendiente de revisión manual de
[`manual-gameplay-checklist.md`](../verification/manual-gameplay-checklist.md).

## Archivos cambiados

- **Godot configuración, escenas y recursos:** `client/godot/project.godot`,
  `scenes/player/player.tscn`, `scenes/ui/telemetry_dashboard.tscn`,
  `scenes/world/mission_control.tscn`, `locales/en.csv`,
  `locales/en.en.translation`.
- **Godot scripts:** `scripts/api_client.gd`, `command_terminal.gd`,
  `game_menu.gd`, `input_manager.gd`, `mission_control.gd`, `mission_hud.gd`,
  `patchesse_placeholder.gd`, `player_controller.gd`,
  `telemetry_dashboard.gd` y sus `.uid` nuevos correspondientes.
- **Godot pruebas:** `tests/movement_smoke_test.gd` y
  `tests/phase_b_functional_test.gd` con su `.uid`.
- **Python/API:** `src/patch_beyond/api/service.py`,
  `src/patch_beyond/commands/processor.py`,
  `src/patch_beyond/commands/registry.py`,
  `tests/integration/test_local_api.py`,
  `docs/api/local-api-contract.md`.
- **Gameplay/verificación:** `docs/gameplay/controls.md`,
  `player-controller.md`, `ui-ux.md`,
  `docs/verification/ui-functional-matrix.md`,
  `manual-gameplay-checklist.md`, `RTM.md`, `VVP.md`.
- **Arquitectura e informes:** `README.md`, `CHANGELOG.md`,
  `docs/architecture/SAD.md`, `godot-architecture.md`,
  `docs/research/phase-b-report.md` y este informe.

El árbol local conserva estos cambios sin commit, merge o push; no se
descartaron cambios.

## Límites y riesgos restantes

- La inspección visual solo cubrió el arranque en una resolución; tamaños
  alternativos, fullscreen, alto contraste, lector de pantalla y navegación
  manual completa siguen pendientes.
- No se simuló manualmente la detención del proceso Python desde la ventana;
  los errores de API y contrato están cubiertos en pruebas Python, pero el
  recorrido visual de reconexión está en el checklist.
- El API mantiene una sola sesión volátil por proceso. Si la sesión ya existe
  y este cliente no conserva el token, el comportamiento deliberado es informar
  del estado, no reiniciar ni reconectar en silencio.
- Los valores de altura de salto son una animación 2D, no una dimensión física.
- ERS-001 v0.6 no está disponible; no se declara conformidad total con ERS.

## Siguiente trabajo

Completar el checklist manual y la revisión de accesibilidad, obtener la ERS
autorizada antes de cambiar requisitos, y conservar la separación entre
presentación Godot y autoridad científica Python.

## Actualización visual y UX — 4 de diciembre de 2026

La iteración posterior se describe en el [informe de operaciones guiadas de Fase B](phase-b-mission-operations-report.md).

Esta actualización amplía y sustituye la limitación de inspección visual de
una sola resolución anotada arriba. Los cambios continúan locales en
`codex/phase-b-movement-fix`; no se hizo commit, merge ni push.

### Causas visuales encontradas

| Hallazgo | Causa | Corrección |
|---|---|---|
| El sidebar invadía el mapa | El panel se configuraba como rectángulo completo y sus offsets suponían un anclaje derecho que no estaba aplicado. | Anclar ambos lados al borde derecho; limitar su ancho y probar límites en cinco tamaños. |
| Las métricas se cortaban en 720p | Dos tarjetas con ancho mínimo y sus márgenes excedían el ancho interior del panel compacto. | Una columna en el panel compacto, rejillas contenidas en el scroll y comprobación automatizada de desborde horizontal. |
| El menú repetía “Resume” | Se renderizaba una acción en la lista y otra fija al pie del shell. | Eliminar la acción fija; cada vista mantiene una acción de volver apropiada. |
| El gato tapaba el nombre de la consola | La etiqueta del mundo se ubicaba bajo Patchesse al activar la proximidad. | Ocultar la etiqueta redundante de la consola; el prompt contextual identifica la acción. |

### Cambios

- Se añadieron un tema Godot central, colores semánticos, estados de botones y
  campos, foco visible, tamaño lógico inicial 1280×720 y migración de opciones
  guardadas de resolución.
- Se organizó el HUD en header, sidebar científica desplazable, prompt
  contextual y barra inferior independiente. Menú, terminal y telemetría usan
  sus paneles y contenedores propios.
- Se incorporaron fondo original de instalación ficticia y sprite sheet
  provisional de Patchesse; no se modificó el motor científico Python ni se
  eliminó ninguna colisión.
- Se añadió `client/godot/tests/visual_capture_test.gd` y capturas en
  `docs/verification/screenshots/`. El runner comprueba el layout y captura la
  API conectada si encuentra una instancia local nueva.
- Los documentos de diseño, procedencia y layout están en `docs/design/`.

### Verificación de esta actualización

| Comprobación | Resultado |
|---|---|
| Importación/editor headless, Godot 4.7.2 | PASS; recursos, traducción y scripts importados. Godot emitió `Safe save failed` al guardar preferencias del editor en el perfil aislado; no hubo errores de importación ni de carga de scripts. |
| Escena principal headless (`--quit-after 8`) | PASS, código 0. |
| Capturas de ventana 1280×720, 1366×768, 1600×900, 1920×1080 y 2560×1440 | PASS; el runner confirmó límites del HUD y rejillas. |
| Fullscreen y vistas de prompt, menú, controles, ajustes, terminal, telemetría y reinicio | PASS; fullscreen verificado en el monitor disponible a 1920×1080. |
| `movement_smoke_test.gd` | PASS: cambio real de posición, WASD, flechas, diagonal, colisión, estación, recuperación de UI, reloj y API. |
| `phase_b_functional_test.gd` | PASS: HUD, ajustes y controles, atajos, terminal, pausa/escala, telemetría, round trip y reset con confirmación. |
| `pytest -q` | PASS: 85 pruebas en 5.01 s, incluidas ocho pruebas de API local. El primer intento sandbox bloqueó sockets; la repetición autorizada usó loopback `127.0.0.1`. |

### Limitaciones restantes

- No se comprobó manualmente el teclado físico, lector de pantalla, UI scale
  0.8/1.0/1.5, alto contraste ni redimensionamiento interactivo; véase
  [`manual-gameplay-checklist.md`](../verification/manual-gameplay-checklist.md).
- Fullscreen solo se observó a 1920×1080. Las otras dimensiones fueron
  capturas en ventana; Godot mantuvo viewport lógico 1280×720 y escaló el
  CanvasItem con aspecto conservado.
- El fondo es una ilustración única con colisiones independientes, no un
  `TileMapLayer`; 16×16 es la referencia de escala para piezas modulares
  futuras, no un tileset existente.
- Los recursos visuales y Patchesse continúan provisionales hasta aprobación
  artística. El adjunto recibido no incluía imágenes de referencia; la
  dirección aplicada parte del texto del brief. La procedencia se documenta en
  `docs/design/asset-licenses.md`.
- El diálogo de reinicio se implementó como un modal `Control` con el tema
  compartido y Cancelar enfocado por defecto. Su uso con teclado y lector de
  pantalla aún requiere revisión manual.
