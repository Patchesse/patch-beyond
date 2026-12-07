# Matriz de verificación visual — Phase B

## Capturas y layout

El juego abre con el menú de lanzamiento; la captura muestra **Start Training Mission**, que lleva a MCC-01 sin iniciar automáticamente la misión. El [briefing MCC](screenshots/training-mcc-available.png) muestra la acción explícita **Start Mission**. También conserva capturas de
[puerta cerrada](screenshots/training-door-closed.png), [puerta abierta](screenshots/training-door-open.png),
[COM](screenshots/training-com.png), [TLM](screenshots/training-telemetry.png),
[NAV con un enlace activo](screenshots/training-nav-connected.png),
[ENG](screenshots/training-eng-connected.png), [MCC](screenshots/workstation-control.png)
y [pantalla de finalización 8/8](screenshots/training-complete.png). La
[estación COM sin conexión](screenshots/communications-workstation-offline.png)
documenta el estado inicial de esa pantalla.
El [texto largo de prueba](screenshots/training-long-copy-layout.png) comprueba el ajuste
del sidebar con contenido extendido. El [cuaderno a 1280×720](screenshots/notebook-1280x720.png) también se captura en las cinco resoluciones de la matriz. La traducción completa de las nuevas vistas sigue pendiente.

Ejecutor: `client/godot/tests/visual_capture_test.gd`, Godot
4.7.2.stable. El script inicia la escena gráfica, guarda PNG y falla si el
header, sidebar o barra inferior salen del viewport, o si una rejilla del
sidebar rebasa horizontalmente el área de scroll. Desde el 6 de diciembre
también falla si el sidebar se superpone a la barra inferior o si conexión y
reloj quedan fuera del panel. También valida el panel del
cuaderno en cinco tamaños, la keycap cuadrada de interacción, etiquetas de
estación, destino MCC, cajas de texto de la visualización y valores alternativos
de distancia/tiempo. Se revisaron visualmente las capturas de las estaciones y
el cuaderno.

| Tamaño solicitado | Ventana/captura | Resultado | Evidencia |
|---|---|---|---|
| 1280 × 720 | Ventana | PASS; viewport lógico 1280 × 720. | [Main 1280×720](screenshots/main-windowed-1280x720.png) |
| 1366 × 768 | Ventana | PASS; cliente reportó 1366 × 768 y captura 1365 × 768 por redondeo del gestor de ventanas. | [Main 1366×768](screenshots/main-windowed-1366x768.png) |
| 1600 × 900 | Ventana | PASS; sin elementos HUD fuera de límites. | [Main 1600×900](screenshots/main-windowed-1600x900.png) |
| 1920 × 1080 | Ventana | PASS; sin elementos HUD fuera de límites. | [Main 1920×1080](screenshots/main-windowed-1920x1080.png) |
| 2560 × 1440 | Ventana | PASS; sin elementos HUD fuera de límites. | [Main 2560×1440](screenshots/main-windowed-2560x1440.png) |
| 1920 × 1080 | Pantalla completa del monitor disponible | PASS; esta es la única resolución fullscreen observada en esta máquina. | [Fullscreen](screenshots/main-fullscreen-current-display.png) |

La bienvenida del tutorial se capturó también en las cinco medidas:
[1280×720](screenshots/tutorial-welcome-1280x720.png),
[1366×768](screenshots/tutorial-welcome-1366x768.png),
[1600×900](screenshots/tutorial-welcome-1600x900.png),
[1920×1080](screenshots/tutorial-welcome-1920x1080.png) y
[2560×1440](screenshots/tutorial-welcome-2560x1440.png). La prueba integrada
capturó COM con estado Python real y **Next Event**, además de TLM con valor,
unidad, procedencia, versión del modelo y hora de recepción visibles sin
desplazar el paquete.

El cuaderno se capturó en las cinco resoluciones de ventana: [1280×720](screenshots/notebook-1280x720.png), [1366×768](screenshots/notebook-1366x768.png), [1600×900](screenshots/notebook-1600x900.png), [1920×1080](screenshots/notebook-1920x1080.png) y [2560×1440](screenshots/notebook-2560x1440.png).

Capturas complementarias a 1280 × 720:

- [Menú inicial de lanzamiento](screenshots/launch-menu.png)
- [Prompt real de la estación](screenshots/interaction-prompt.png)
- [HUD conectado a la API local](screenshots/main-api-connected.png)
- [Menú](screenshots/game-menu.png), [controles](screenshots/controls-settings.png)
  y [ajustes de pantalla](screenshots/display-settings.png)
- [Terminal desconectada](screenshots/command-terminal-disconnected.png) y
  [telemetría sin datos](screenshots/telemetry-empty.png)
- [Confirmación de reinicio](screenshots/reset-confirmation.png)
- [Briefing MCC disponible](screenshots/training-mcc-available.png) y [cuaderno](screenshots/notebook-1280x720.png)
- [COM conectado y comando en tránsito](screenshots/training-command.png),
  [guía de respuesta en COM-01](screenshots/training-response-guidance.png),
  [telemetría recibida](screenshots/training-telemetry.png) y [misión completa](screenshots/training-complete.png)

La captura de HUD conectado se produce solo si el ejecutor encuentra una API
local nueva en el puerto indicado por `PATCH_BEYOND_API_PORT`. Las capturas de
terminal y telemetría vacías son deliberadas para comprobar su estado sin
datos; la integración de API con valores reales se valida aparte mediante la
prueba funcional.

## Observaciones

- La vista usa un fondo 16:9 sin deformarlo, el personaje conserva su tamaño
  visual relativo y las colisiones permanecen como nodos separados del arte.
- El prompt contextual aparece en una franja independiente de la barra de
  controles. La etiqueta redundante de la consola central se ocultó para que
  Patchesse no la cubra al acercarse.
- El sidebar queda separado de la barra de controles en 720p; las métricas y
  acciones de simulación secundarias usan scroll vertical dentro de su panel.
- La confirmación de reinicio usa un modal `Control` de la misma paleta; Cancelar
  recibe el foco inicial y Escape cierra primero el diálogo.
- No se vieron paneles fuera del viewport ni desbordes horizontales en las
  regiones verificadas. El contenido vertical del sidebar y los paneles se
  desplaza en lugar de solaparse.
- El estado de propagación COM cabe en una línea junto al esquema del vehículo;
  TLM mantiene visible la unidad y la procedencia del último paquete.
- La keycap de interacción mantiene proporción cuadrada y la prueba verifica
  que el marcador MCC no tape el nombre de estación.
- Se verificó que los textos de Tierra, vehículo y estado no se solapan, y que
  distancia/ida/procesamiento cambian con valores de prueba alternativos.

## Pendiente de validación manual

- Teclado y ratón físicos, navegación completa por foco y movimiento mientras
  una ventana de juego está visible.
- Escala de interfaz 0.8/1.0/1.5, lectores de pantalla, alto contraste y
  auditoría formal WCAG.
- Pantalla completa en monitores distintos a 1920 × 1080 y arrastre/redimensión
  manual de ventana mientras el juego está abierto.
- Aprobación artística de los recursos generados provisionalmente.
- Comparación contra las imágenes de referencia del desarrollador; el archivo
  adjunto recibido contenía texto, pero no imágenes.
