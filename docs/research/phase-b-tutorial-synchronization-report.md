# Phase B — Sincronización del tutorial y recuperación de Mission 00

**Fecha:** 7 de diciembre de 2026. **Alcance:** Godot, Mission 00, guía
contextual, panel de datos y regresiones. Python continúa siendo la autoridad
para el reloj, eventos, comandos, sesión y telemetría.

## Bloqueadores de Mission 00

### Objetivo 6: respuesta COM-01 → inspección TLM-01

El objetivo real es `receive-response`, orden 6, con dos acciones obligatorias:

1. Permanecer en COM-01 y usar **Next Event** hasta que Python confirme el
   retorno de `request_telemetry`. El reloj inicia pausado; esperar en tiempo
   real no procesa eventos.
2. Ir a TLM-01, abrir Telemetry e inspeccionar el paquete entregado, incluidos
   valor, unidad, hora virtual y procedencia `Simulated`.

La causa raíz era una desincronización de la capa Godot: al recibir un cambio
de estado de Python, el director de tutorial omitía `guide.ingest_state()` si
el tutorial independiente estaba activo. Además, el guía podía tratar el
comando completado como evidencia de respuesta desde cualquier ubicación. Si
`record("response")` se rechazaba por estación incorrecta, se podía perder el
ID del comando antes de registrar evidencia válida. Así la instrucción se
quedaba obsoleta o el jugador no podía completar el paso desde el lugar
esperado.

Ahora el estado de Python siempre llega al guía de misión; el avance de
`response` se conserva pendiente hasta autorizar COM-01, y el ID no se descarta
antes de aceptar la evidencia. La telemetría solo completa el segundo evento
en TLM-01. La prueba de integración recorre Mission 00 completa; la prueba de
progreso reproduce la respuesta fuera de estación y la acepta al volver a COM.

### Panel Simulation Data and Controls

El panel lateral sí contenía los datos y controles, pero estaban en un
`ScrollContainer` al final de una barra de altura fija. A 1280×720, los
elementos permanentes consumían el espacio disponible. El acordeón cambiaba su
estado a abierto mientras la zona desplazable quedaba recortada o sin altura
útil; parecía un panel vacío.

Se trasladó el contenido a un diálogo centrado, desplazable y con cierre
propio. A 1280×720 muestra la hora virtual, estado pausado/en marcha, estado de
misión, escala, eventos pendientes, próximo evento y comando actual. Incluye
Pause, Resume, Next Event, escalas, navegación y comentarios operacionales. Si
no hay un evento programado se muestra explícitamente `Next event: —`. Escape y
el botón **Close** cierran el diálogo y devuelven el foco.

La prueba gráfica confirma la región visible, el scroll hasta navegación y el
cierre con una sesión Python local. Los botones conservan las señales que
invocan el API Python; `phase_b_functional_test.gd` verifica Pause/Resume,
escala, Next Event, el tiempo y la respuesta de telemetría.

## Tutorial y acciones guiadas

El progreso de lecciones independientes permanece separado del contador fijo
de ocho objetivos. La ayuda y la guía consultan la misión, el evento Python,
la estación y la interfaz abierta para presentar la próxima acción actual.
Durante el uso de una estación, la tarjeta **CURRENT ACTION** mantiene la
instrucción visible dentro del layout y el panel flotante del tutorial se
oculta. Al cerrar la interfaz se recupera la lección. Los paneles transparentes
permiten propagación de entrada; el indicador decorativo ignora el ratón.

`GuidedAction` ahora incluye una ruta estable al control activo además de la
ruta de estación. En TLM-01 la guía marca el valor de estado que Python
confirmó como correcto; después de elegirlo, el objetivo de control deja de
marcar una respuesta obsoleta. El indicador dibuja un contorno de alto contraste y una
flecha animada alrededor de un único control real; actualiza la geometría del
objetivo con el layout y el tamaño de ventana. Configuración incluye **Reduce
motion**, que deja el indicador estático. La captura MCC muestra el puntero
apuntando a **Start Mission** sin tapar el botón.

## Ubicación, movimiento y progreso

- F4 y el envío de comandos requieren estar en COM-01; MCC-01 conserva el
  inicio, revisión y confirmación de la misión.
- Durante el objetivo 6, abrir Telemetry y registrar su inspección requiere
  TLM-01. Cuando Python ya entregó un paquete, F3 permite revisar esa telemetría
  desde otra estación sin avanzar el objetivo. El botón de nueva solicitud del
  panel queda desactivado fuera de COM-01 y explica dónde transmitirla.
- Se conservan puertas, colisiones y controlador de `CharacterBody2D`.
- No se reprodujo el parpadeo de agachado en `player_controller.gd`. La prueba
  anterior tomaba la muestra antes de que física procesara pulsación/liberación;
  el humo ahora estabiliza los frames y mantiene Ctrl durante 600 frames (10 s).
  Se verifican postura, velocidad reducida y liberación sin cambiar el
  controlador que ya funcionaba.
- Mission 00 sigue con IDs obligatorios únicos y denominador fijo 8/8. Lecciones
  y NAV opcional no alteran ese total. Comandos/eventos duplicados y sesiones
  antiguas no duplican progreso.
- Operaciones de Notebook ya verifican guardar, buscar, deduplicar, abrir,
  eliminar y recargar entradas en otro proceso. La guía de misión y sus notas
  usan la persistencia local existente.

## Estado de los 13 criterios pendientes

La evaluación manual de origen indicaba **18/31 aceptados** y **13/31
pendientes o fallidos**. Se conserva ese resultado; las pruebas automatizadas y
las capturas no sustituyen la aceptación del desarrollador. Para esta iteración,
los estados significan evidencia técnica disponible, con aceptación humana
todavía pendiente:

| ID | Criterio original | Evidencia técnica actual | Estado de aceptación |
|---|---|---|---|
| PB-QA-001 | Inicio de misión poco obvio | Menú ofrece Start Training Mission; MCC tiene Start Mission; ruta y acción se probaron | Corregido técnicamente; aceptación manual pendiente |
| PB-QA-002 | Nombres de zona poco visibles | Rótulos y pantallas capturados en cinco tamaños | Parcial; falta aprobación manual de lectura/contraste |
| PB-QA-003 | No completar step 6 sin ayuda | Prueba de Mission 00 y autorización COM/TLM; guía dice la operación vigente | Corregido y automatizado; aceptación manual pendiente |
| PB-QA-004 | Progresión inconsistente | IDs únicos, evidencia ordenada y total fijo en `mission_progress_test.gd` | Corregido y automatizado |
| PB-QA-005 | Misión completa no fiable | Recorrido integrado 8/8, revisión, finalización y reinicio | Corregido y automatizado |
| PB-QA-006 | Keycap E poco cuadrada/contextual | Prueba/captura del prompt con keycap cuadrada y binding actual | Evidencia visual; aprobación manual pendiente |
| PB-QA-007 | Controles persistentes poco organizados | Matriz de layout y capturas a cinco tamaños; barra inferior persistente | Verificado en pantallas cubiertas; aceptación manual pendiente |
| PB-QA-008 | Guardado de instrucciones poco fiable | Prueba de guardado y confirmación del Notebook | Corregido y automatizado |
| PB-QA-009 | Ver y eliminar entradas del Notebook | Búsqueda, apertura y eliminación cubiertas por prueba | Corregido y automatizado |
| PB-QA-010 | Persistencia tras reiniciar | Prueba de escritura y lectura en procesos Godot distintos | Corregido y automatizado |
| PB-QA-011 | Interfaces confusas o cargadas de texto | Tarjeta de una acción, ayuda detallada separada y capturas de estaciones | Parcial; revisión humana de comprensión pendiente |
| PB-QA-012 | Gráficas científicas poco claras | Capturas COM/NAV/TLM, valores etiquetados y procedencia simulada | Parcial; comprensión y aprobación científica/manual pendientes |
| PB-QA-013 | Comandos poco visibles | Catálogo soportado por Python, búsqueda y flujo manual probados | Corregido técnicamente; aceptación manual pendiente |

Los elementos 001–013 están atendidos técnicamente donde se señala; la tabla
no afirma una nueva puntuación manual. Los criterios 002, 006, 007, 011, 012 y
013 necesitan que el desarrollador confirme legibilidad, intención y facilidad
de descubrimiento en su equipo.

## Otros defectos informados

| Informe | Resultado |
|---|---|
| Crouch alterna mientras Ctrl se sostiene | No reproducido en el controlador; humo de 10 s pasa tras sincronizar la muestra con física. |
| Tutorial cubre u obstruye estaciones | Corregido: oculto al abrir una interfaz; guía corta incrustada en workstation. |
| Texto con bajo contraste o elementos solapados | Las capturas comprueban geometría cubierta; no se ejecutó auditoría WCAG ni lectores de pantalla. Pendiente revisión manual. |
| Tutorial no refleja avance de misión | Corregido: `apply_state` siempre ingiere estado; la lección y el contador de misión se mantienen independientes. |
| No explica cada acción de estación | Corregido para la ruta objetivo con prompt contextual y acción visible; siguen pendientes pruebas de aceptación manual. |
| Panel de simulación vacío/inaccesible | Corregido: el scroll no tenía espacio en la barra lateral; nuevo diálogo probado conectado y en 720p. |
| Acciones desde estación incorrecta | Corregido: autorización física compartida por atajos y evidencia de misión. |
| Demasiada lectura | Una acción inmediata visible; detalle queda en ayuda expandible/Notebook. La preferencia de carga cognitiva necesita evaluación humana. |

## Archivos

**Godot:** `scripts/guided_action.gd` (nuevo), `scripts/guided_action_indicator.gd`
(nuevo), `guided_mission.gd`, `game_menu.gd`, `input_manager.gd`,
`mission_control.gd`, `mission_hud.gd`, `telemetry_dashboard.gd`,
`training_director.gd` y `training_workstation.gd`.

**Regresión:** `tests/mission_location_authorization_test.gd` (nuevo),
`mission_progress_test.gd`, `movement_smoke_test.gd`,
`phase_b_functional_test.gd` y `visual_capture_test.gd`.

**Evidencia/documentación:** gameplay matrix, VVP y capturas actualizadas en
`docs/verification/screenshots/`, incluida la vista del panel científico.
No se cambió código fuente Python ni el motor científico.

## Pruebas ejecutadas

| Prueba | Resultado |
|---|---|
| Godot 4.7.2 `--headless --editor --path client/godot --quit` | Importación y registro de clases correctos. Godot mostró un aviso intermitente de guardado seguro bajo el perfil temporal; el comando terminó con éxito. |
| `mission_location_authorization_test.gd` | PASS: estación autorizada, GuidedAction estable, objetivo MCC real, indicador sin interceptar entrada, preferencia estática, inspección TLM requerida en el objetivo 6 y telemetría previa visible globalmente. |
| `mission_progress_test.gd` | PASS: progreso obligatorio estable, duplicados/orden, rechazos, sesiones viejas, NAV opcional, reset y tutorial separado. |
| `navigation_guidance_test.gd` | PASS: ruta AStar transitable, puertas cerradas, actualización y ocultamiento al abrir workstation. |
| `movement_smoke_test.gd` + API Python nueva | PASS: posición real, WASD/flechas, diagonal, colisiones, interacción, recuperación UI, Ctrl sostenido 10 s, reloj detenido y API. |
| `phase_b_functional_test.gd` + API Python nueva | PASS: movimiento y lecciones, HUD, settings/rebinding, foco/Escape, pausa/escala, comandos, telemetría, reinicio y Reduce motion. |
| `guided_mission_test.gd` + API Python nueva | PASS: 8 objetivos, respuesta Python 2.25 s, puertas/colisiones, NAV opcional, resultados, revisión global de la telemetría recibida, fin y reinicio. |
| `visual_capture_test.gd` gráfico + API Python nueva | PASS: cinco tamaños, fullscreen, zonas, menús, estaciones; panel centrado dentro de 1280×720, reloj/estado, controles, scroll y cierre. Capturas renderizadas con OpenGL 3.3/NVIDIA RTX 2050. |
| Python Phase A/B anterior | PASS: `pytest` 90/90, Ruff format/lint, mypy estricto, `pip check` y CLI. Se volvió a integrar mediante API local; ningún fuente Python cambió en esta iteración. |

Las integraciones Godot↔Python solo usan `127.0.0.1`. La última captura
gráfica finalizó con código 0; en una corrida anterior hubo un fallo transitorio
al guardar un PNG, resuelto por el reintento ya existente. El ERS-001 v0.6 y las
imágenes de referencia no estaban en el checkout/adjunto; la auditoría visual
no certifica fidelidad a esos originales.

## Recorrido breve de Mission 00

1. En el menú, elige **Start Training Mission** o **Start Tutorial**. Para
   aprender primero, completa tutoriales cuando quieras; no alteran el contador.
2. Sigue la ruta a MCC-01, usa E, lee el briefing y selecciona **Start Mission**.
3. Sigue señales COM. Abre la puerta con E, crúzala y usa COM-01.
4. Lee el retardo del enlace, reconoce el estado y en Terminal escribe
   `request_telemetry`; selecciona **Send**.
5. En COM-01 selecciona **Next Event** hasta que Python confirme la respuesta.
   El reloj comienza pausado; Next Event avanza cada evento pendiente.
6. Ve a TLM-01, abre Telemetry y revisa estado, unidad, hora y procedencia.
   Selecciona el estado que coincide con la medición.
7. Regresa a MCC-01 y revisa el resultado. Selecciona **Acknowledge results**.
   La misión debe quedar en 8/8.
8. Para repetir, elige **Restart Mission**, lee la confirmación y confirma el
   reinicio. Para conservar la sesión, cierra el cuadro de confirmación.

## Aceptación manual pendiente

Se necesita que el desarrollador confirme teclado/ratón físicos, crouch cerca
de puertas y terminales, legibilidad de rótulos, contraste, comprensión de los
gráficos, navegación por teclado, lector de pantalla, localización y aprobación
artística. Por requisito, la calificación 18/31 permanece como el resultado
manual original hasta que se vuelva a ejecutar y aceptar esa matriz.

Los cambios quedan solo en el árbol local. No se creó commit, no se hizo merge
y no se subió nada.
