# Colisiones y superficie transitable

La escena usa coordenadas lógicas de 1280 × 720. El arte de la instalación es un fondo de una sola pieza. `FacilityLayout` describe por separado las dimensiones pequeñas de las huellas sólidas. La capa 1 bloquea al personaje y la capa 2 identifica objetos interactivos. Las señales y adornos son visuales. La máscara del área de interacción escucha solo la capa 2.

| Elemento | Representación |
|---|---|
| Patchesse | `CharacterBody2D` con cápsula de 16 × 20 y máscara 1 |
| Muros y mobiliario | Rectángulos de huella en cuerpo estático |
| Puertas | Capa 3 cerradas y capa 2 abiertas, con comprobación física de ocupación |
| Estaciones | Cuerpo estático identificado y detectado por el área de proximidad |
| Altura visual | Capas del dibujo ancladas al pie de algunos objetos, ordenadas por Y |

En compilaciones de desarrollo, F8 muestra las huellas y centros de celdas despejadas en una cuadrícula lógica de 16 px. El mapa de depuración es una aproximación geométrica, con el contorno de las puertas bloqueadas superpuesto. El cuerpo de física sigue siendo la autoridad. El fondo no se ha convertido en un tileset reutilizable. Las zonas de circulación y los accesos se verifican en la escena real.
