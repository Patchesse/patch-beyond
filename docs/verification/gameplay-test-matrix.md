# Matriz de física y navegación

| Verificación | Evidencia |
|---|---|
| WASD, flechas, cambio real de posición, diagonal, sprint, agacharse y salto visual | `movement_smoke_test.gd` |
| Acceso COM, umbral ocupado, cruce, maquinaria y recorrido hacia TLM | `guided_mission_test.gd` |
| Menú, controles, atajos, foco y reinicio explícito | `phase_b_functional_test.gd` |
| Inicio explícito en MCC y reanudación sin duplicar sesión o progreso | `guided_mission_test.gd`, `mission_progress_test.gd` |
| Ayuda de comandos buscable, entrada manual y sin autollenado | `guided_mission_test.gd`, `phase_b_functional_test.gd` |
| Tutorial independiente preserva sesión y progreso; movimiento sigue con reloj Python pausado | `phase_b_functional_test.gd`, `movement_smoke_test.gd` |
| Cuaderno: categorías, búsqueda, guardado, deduplicación, abrir, eliminar, persistencia y atajo J | `operations_notebook_test.gd`, `phase_b_functional_test.gd` |
| Destinos y rótulos de estación sin solapamiento; keycap cuadrado; textos del vehículo separados | `visual_capture_test.gd` |
| Visualización de colisiones | F8 en desarrollo |
| Rutas secundarias, cámara y orden por profundidad para cada píxel de arte | Recorrido manual pendiente |

Los tests automatizados introducen eventos de entrada y comprueban desplazamientos y condiciones del mundo. La inspección de arte y los dispositivos de entrada físicos se registran por separado.
