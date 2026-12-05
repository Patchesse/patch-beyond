# Arquitectura y distribución de UI — Phase B

## Vista de escena

```text
MissionControl (Node2D)
├── escenario 2D
│   ├── RoomArt (Sprite2D, z = -100)
│   ├── paredes / colisiones (StaticBody2D)
│   ├── estaciones interactuables
│   └── Patchesse (CharacterBody2D)
└── UI (CanvasLayer)
    ├── MissionHUD (Control)
    │   ├── header persistente (arriba a la derecha)
    │   ├── sidebar científica (derecha, ScrollContainer)
    │   ├── prompt contextual (zona inferior izquierda)
    │   └── barra de controles (borde inferior)
    ├── GameMenu (overlay centrado y vistas de ajustes/ayuda)
    ├── CommandTerminal (overlay con catálogo y transcript desplazables)
    └── TelemetryDashboard (overlay con mediciones agrupadas)
```

La interfaz vive en un `CanvasLayer`; las imágenes decorativas no se usan
como controles y el movimiento conserva sus colisiones. Los paneles usan
anclajes, contenedores, tamaños mínimos y scroll. El terminal divide el
catálogo del historial con `HSplitContainer`; telemetría agrupa cada dato con
valor, unidad y metadatos disponibles.

## Reglas del layout

- Ventana y viewport lógico inicial: 1280 × 720.
- `window/stretch/mode = canvas_items` y aspecto `keep`: las capturas conservan
  16:9, sin deformar la relación de aspecto.
- El header se alinea al margen derecho, encima del panel de simulación.
- El panel derecho ocupa 24 % del ancho lógico, limitado a 300–400 unidades;
  el contenido largo se desplaza. A menos de 1180 unidades se ofrece un botón
  para abrirlo.
- El prompt aparece por encima de la barra inferior y solo cuando Patchesse
  está dentro del rango de una estación.
- La barra inferior ocupa su propia franja, con las asignaciones actuales de
  teclas.
- Menú y paneles usan overlays centrados con márgenes relativos. Al cerrar
  terminal o telemetría, el controlador devuelve el movimiento y el foco al
  HUD.
- La ventana mantiene un tamaño lógico fijo y escala el CanvasItem en ventanas
  mayores; el UI scale del usuario sigue disponible desde ajustes. Esta
  estrategia se verificó en los tamaños de la matriz, pero no preserva un
  tamaño físico de fuente idéntico a través de todos los DPI.

La revisión Mission 00 añade un Mission Guide plegable y recoloca el prompt en la parte superior izquierda; el jugador inicia junto al briefing MCC-01 y las señales distinguen REC-01, COM-01, NAV-01, TLM-01, ENG-01 y MCC-01. COM incluye monitores separados para enlace, señal y guía. NAV, ENG y MCC presentan vistas con una capa de bloqueo mientras la estación está abierta.

## Evidencia

Los screenshots revisados están en
[`docs/verification/visual-test-matrix.md`](../verification/visual-test-matrix.md).
El script `client/godot/tests/visual_capture_test.gd` recorre las cinco medidas
de ventana, prueba límites del HUD y de las rejillas internas, muestra el prompt
de una estación y captura las vistas principales.
