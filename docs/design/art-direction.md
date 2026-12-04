# Dirección artística — PATCH Beyond Phase B

## Dirección

La primera instalación es un centro aeroespacial y científico ficticio visto
desde arriba. El escenario combina paneles de acero azul grisáceo, suelo
modular, iluminación cian y verde, señalización y pasillos transitables. No
representa una instalación de JPL, NASA ni otra organización real.

La prioridad visual es mantener legibles al personaje y a los datos del HUD
sobre un entorno detallado. La identidad provisional de Patchesse es la de un
gato glitcheado cian con acentos magenta; el glitch se limita al diseño del
sprite y no parpadea sobre el texto.

El archivo adjunto recibido contenía el brief textual, sin archivos de imagen
de referencia. Por eso, las imágenes se generaron desde la descripción escrita;
la comparación con referencias visuales del desarrollador queda pendiente.

## Decisiones actuales

- El fondo de la sala se filtra con modo nearest para conservar bordes nítidos.
- La referencia de escala para futuras piezas modulares es una cuadrícula de
  16 × 16 unidades de mundo.
- El fondo actual es una ilustración única, no un `TileMapLayer`. La escena
  separa la imagen de las colisiones `StaticBody2D` y de las estaciones
  interactuables, cuyas posiciones se ajustan manualmente. La conversión a un
  conjunto de tiles reutilizables queda pendiente; la cuadrícula es una regla
  de escala y no una afirmación de que el PNG esté compuesto por tiles.
- La colisión conserva paredes y estaciones; la imagen no sustituye a la
  geometría de juego.
- Las etiquetas del escenario se mantienen fuera del área de paso cuando es
  posible. La etiqueta redundante de la consola principal está oculta; el
  nombre de la acción aparece en el prompt de proximidad.

La revisión Mission 00 reutiliza esta instalación y agrega señalización por estación. Algunas regiones del fondo también se dibujan como capas de primer plano ancladas a huellas. Los paneles científicos usan marcos oscuros y jerarquía cian de lectura. El nuevo adjunto contenía únicamente texto.

## Patchesse

El sprite sheet tiene 1024 × 1536 px, organizado en cuatro columnas y seis
filas de celdas 256 × 256: idle, walk, run, crouch, jump e interact. El
controlador selecciona la fila según el movimiento real; el giro horizontal
refleja la orientación. El salto es visual y no representa altura física.

El personaje y la paleta quedan **provisionales** hasta recibir aprobación
artística. Consulta la procedencia en
[`asset-licenses.md`](asset-licenses.md).
