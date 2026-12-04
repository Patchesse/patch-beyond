# Sistema visual — PATCH Beyond

El tema compartido está en `client/godot/themes/patch_beyond_theme.tres` y se
activa desde `project.godot`. Los estados visuales se aplican a los controles
Godot de menús, HUD, formularios y paneles.

## Tokens de color

| Uso | Color | Aplicación |
|---|---|---|
| Fondo / superficie base | `#17212E` | Paneles y capas de interfaz |
| Superficie elevada | `#1F2E3D` | Paneles secundarios y controles deshabilitados |
| Botón normal | `#293D4F` | Botones interactivos |
| Borde | `#4F6E87` | Contornos y campos |
| Texto principal | `#E3EDF7` | Lectura general y datos |
| Texto secundario | `#94B3C4` | Etiquetas y metadatos |
| Acento HUD | `#62DCEB` | Secciones y navegación |
| Foco | `#61D9E6` | Borde de teclado de 2 px |
| Éxito | `#A1E870` | API conectada y estado correcto |
| Aviso | `#EAC16C` | API conectando y retroalimentación |
| Error | `#C65D68` | API desconectada y errores explícitos |

El estado también se expresa con palabras, no solo con color. Cada botón tiene
estilos normal, hover, pressed, focus y disabled. Los campos de texto tienen
estados normal y focus. Los botones principales de HUD y menú tienen un mínimo
de 40 unidades lógicas de alto; el sidebar y el contenido desbordado usan
scroll.

## Tipografía y espaciado

- Tamaño general del tema: 16 px lógicos.
- Título de producto: 18 px; títulos de panel: 16–22 px.
- Etiquetas de sección: 12 px; leyendas secundarias: 10–12 px.
- Los datos, instrucciones y formularios usan la tipografía legible incluida
  con Godot. No se incorpora una fuente de terceros sin licencia verificada.
- La cuadrícula de arte y colocación para futuras piezas modulares es de
  16 × 16 unidades de mundo; los contenedores usan márgenes de 6–20 unidades.

No hay una fuente pixel-art incluida todavía. Los títulos usan el tema legible
del motor; una fuente decorativa queda pendiente de selección y revisión de
licencia para no reducir la lectura del HUD.

## Componentes

- `PanelContainer` y `Panel` tienen superficies oscuras y bordes suaves.
- Botones tienen borde visible y foco cian de 2 px.
- `LineEdit` y transcript usan fondo oscuro, texto claro, selección cian y
  borde de foco reforzado.
- Éxito, aviso y error se consumen como colores semánticos del tema; el texto
  de estado permanece visible.
- La confirmación de reinicio es un modal `Control` centrado con el tema
  compartido. Empieza con foco en Cancelar; Escape cierra primero ese modal.

La revisión actual cubre contraste visual y foco visible en capturas. No se ha
ejecutado una auditoría WCAG completa, navegación con lector de pantalla ni
validación de contraste automatizada.
