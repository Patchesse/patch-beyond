# Informe de operaciones guiadas de Fase B

## Estado inicial y causas

La rama local `codex/phase-b-movement-fix` ya tenía cambios de la actualización visual pendientes de commit. Se conservaron. Los dos adjuntos disponibles contenían texto. La dirección artística se basó en ese texto y en el arte ya registrado. La ERS original no estaba disponible como archivo en el checkout. Las nuevas trazas se registran como propuestas.

| Problema | Causa confirmada | Resolución |
|---|---|---|
| Los muebles visibles no siempre bloqueaban | Las colisiones iniciales cubrían paredes generales y dos estaciones | Huellas físicas para mobiliario, particiones y accesos |
| Las puertas del arte eran decorativas | La escena carecía de máquina de estados | Puertas reutilizables animadas con comprobación de ocupación |
| El usuario no sabía qué hacer después | El HUD mostraba información global sin un flujo de objetivos | Guía persistente, datos versionados y eventos de progreso |
| Volver al juego desde una vista secundaria requería varios pasos | La mayoría de vistas solo ofrecían volver al menú | Back to Game cierra el menú y devuelve el foco y la entrada |
| El resultado podía verse en tránsito | La API publicaba el resultado procesado antes del evento de llegada | La respuesta y el paquete se publican al registrar la recepción |
| El indicador contextual cubría la zona de inicio | La guía de controles y el aviso usaban el extremo inferior del mapa | Barra más baja y aviso contextual en la esquina superior |

## Arquitectura y recorrido

El servidor Python mantiene el estado científico. Godot controla entrada, física de exploración y vistas. Un cuerpo estático de Godot bloquea el movimiento mientras su capa sólida está activa. El personaje usa velocidad configurable y una cápsula constante. El salto afecta al dibujo. La escena ordena en Y algunas capas recortadas del fondo para dar profundidad.

El recorrido se define en `client/godot/missions/deep_space_001.json`. Un cursor acepta únicamente la evidencia del paso activo. Los hechos de exploración proceden de la escena. Los hechos científicos proceden del identificador y estado del comando registrado por Python. Los resultados permanecen visibles mientras dura la sesión. La recepción en TLM se vincula al paquete del comando guiado.

## Estaciones y procedencia

COM muestra el enlace, el ciclo de transmisión confirmado y controles del reloj. NAV distingue la distancia configurable y la latencia calculada del esquema educativo. El modelo actual carece de trayectoria, vectores de posición y parámetros orbitales. TLM conserva el valor categórico, unidad, fuente, tiempo virtual y versión del modelo. ENG y MCC consultan el registro compartido y presentan el estado, los diagnósticos y el resumen de la misión.

## Archivos

- Configuración: `client/godot/missions/deep_space_001.json`.
- Escena y física: `mission_control.tscn`, `facility_layout.gd`, `facility_door.gd`, `room_art.gd`, `player_controller.gd`.
- Flujo, estaciones e interfaz: `guided_mission.gd`, `training_director.gd`, `training_workstation.gd`, `tracking_schematic.gd`, coordinador, HUD, menú, terminal, telemetría y traducción.
- API y regresión Python: `src/patch_beyond/api/service.py` y `tests/integration/test_local_api.py`.
- Verificación: `guided_mission_test.gd`, `visual_capture_test.gd`, matrices y evidencias en `docs/verification/`.

## Resultados de verificación

| Comprobación | Resultado |
|---|---|
| Dependencias, formato, reglas y tipos de Python | `pip check`, Ruff y mypy pasaron. |
| Regresiones Python | 90 pruebas pasaron, incluidas cinco escalas y comprobaciones de ausencia de respuesta y telemetría durante el retorno. |
| CLI científica | Llegada a 1 s, respuesta a 2.25 s y tres eventos. |
| Godot importación y arranque headless | Código 0. El editor en el perfil aislado emitió un aviso al guardar sus preferencias. |
| Regresiones Godot de movimiento y funcionalidad | Ambas pasaron usando el servicio de loopback. |
| Mission 00 | Recorrido desde el briefing MCC-01 hasta finalización: inicio explícito, reanudación sin duplicados, consultas reales, interpretación rechazada, NAV y reinicio. |
| Verificación gráfica | Capturas en cinco tamaños de ventana, pantalla completa en el monitor 1920 × 1080 y vistas del recorrido. La revisión del español se limitó a una muestra de texto largo. |

Las evidencias gráficas y las dimensiones capturadas están en la [matriz visual](../verification/visual-test-matrix.md).

## Cómo jugar

Desde PowerShell, inicia ambos procesos en terminales separadas.

```powershell
Set-Location "C:\Users\patch\Documents\patch-beyond"
.\.venv\Scripts\python.exe -m patch_beyond.api --port 8765
```

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Users\patch\Documents\patch-beyond\client\godot"
```

Sigue el [recorrido de Mission 00](../gameplay/mission-00-establishing-contact.md). Para repetir, usa el reinicio con confirmación. Al salir se pierden la sesión en memoria y el progreso asociado.

## Límites y aceptación

El fondo sigue siendo un PNG original. La cuadrícula de 16 px se usa en la inspección de geometría. Un tileset editable y una validación integral del orden de profundidad siguen pendientes. También queda pendiente un recorrido manual con teclado y ratón físicos, lector de pantalla, verificación exhaustiva de controles y validación de una traducción completa. El proyecto conserva los cambios locales.
