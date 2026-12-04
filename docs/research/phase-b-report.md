# Informe de ingeniería — Fase B

**Proyecto:** PATCH Beyond — Platform for Aerospace Training, Computing and
Hypothesis Testing
**Fecha:** 3 de diciembre de 2026
**Rama:** `codex/phase-b-interactive-environment`
**Estado:** cambios locales, sin commit ni push

## 1. Estado inicial del repositorio

El checkout estaba limpio en `codex/phase-a-scientific-simulation-engine`,
con `HEAD` en `20ba879` (`feat: implement Phase A simulation engine`), igual a
su referencia `origin/codex/phase-a-scientific-simulation-engine`. Tras
ejecutar las regresiones de Fase A, se creó la rama solicitada
`codex/phase-b-interactive-environment` desde ese commit. No se modificó
`main`, no se descartaron cambios, y no se hizo commit, merge ni push.

El repositorio no contiene `ERS-001_PATCH_Beyond_v0.6.docx`. Se inspeccionaron
el informe de Fase A, arquitectura, plan de verificación, matriz de
trazabilidad, registro de riesgos, fuentes y las interfaces públicas del
motor. La ERS sigue siendo una autoridad pendiente; la matriz usa únicamente
los identificadores y resúmenes incluidos en el encargo. El borrador local
`docs/requirements/SRS.md` no se usó como sustituto.

Se detectó Python 3.13.2. No se encontró un ejecutable de Godot mediante
`PATH`, `where.exe` ni las carpetas estándar de instalación consultadas; por
tanto, no hay una versión exacta de Godot que reportar.

## 2. Arquitectura implementada

Python continúa siendo la fuente de verdad científica. El nuevo paquete
`patch_beyond.api` es una capa HTTP de la biblioteca estándar que llama al
`SimulationEngine`, `CommunicationLink`, `CommandProcessor` y generador de
telemetría existentes. No repite la fórmula de latencia ni ejecuta comandos
del sistema operativo.

El servicio acepta conexiones solo en `127.0.0.1`. Un `RLock` serializa el
acceso a estado mutable. La primera inicialización devuelve un token de sesión
aleatorio; las rutas posteriores lo requieren. La ruta de comandos usa
`request_id` como clave de idempotencia, de modo que repetir una misma
solicitud no encola dos comandos. Los eventos siguen el orden determinista del
motor y el modelo existente de propagación, procesamiento y retorno.

Se añadió `SimulationEngine.advance_real_time()`. Recibe un intervalo
explícito, aplica la escala configurada y procesa los eventos antes del
tiempo objetivo. La pausa ignora ese avance virtual, mientras que
`process_next_event()` sigue siendo un paso explícito de un evento.

Godot queda como cliente de presentación. `HTTPRequest` comunica con el API;
la escena contiene un jugador `CharacterBody2D`, sala y estaciones ficticias,
panel de estado y controles de tiempo, terminal de comandos permitidos y
panel de telemetría. El arte de Patchesse es un placeholder geométrico y no
fija el diseño final.

## 3. Dependencias introducidas

No se añadieron dependencias Python de ejecución ni se cambió
`requirements-dev.lock`. El servicio usa `http.server`, `threading`, `json`,
`hmac` y `secrets` de la biblioteca estándar. Godot es una herramienta
externa del cliente; no se detectó en este entorno.

## 4. Decisiones técnicas y justificación

**FastAPI se evaluó, pero no se adoptó.** El proyecto oficial publica licencia
MIT y depende de Starlette y Pydantic. Su validación declarativa, OpenAPI y
cliente de pruebas son ventajas reales; para aceptar tráfico también requiere
un servidor ASGI como Uvicorn. Para este conjunto pequeño de rutas locales,
el servidor estándar reduce dependencias y mantiene la meta offline. El costo
es mantener manualmente la validación y el contrato JSON. La evaluación está
en `docs/architecture/decisions/ADR-001-local-api.md`.

El contrato usa JSON estructurado, errores uniformes y un token por sesión.
El API serializa el acceso a estado; el cliente Godot encola escrituras. Godot
reintenta como máximo una vez las lecturas seguras. No reenvía automáticamente
comandos, pausas, avances ni reinicios, pues podría desconocer si el servidor
ya los aplicó.

El cliente acumula tiempo real mientras la simulación está activa y manda
intervalos al motor. La escala cambia la rapidez virtual; la pausa congela el
reloj; el paso de evento ejecuta un solo evento. La frecuencia de cuadros
puede influir en la actualización visible, pero los tiempos programados y las
latencias físicas permanecen en el motor Python.

## 5. Archivos creados o modificados

- **API y motor:** `src/patch_beyond/api/`,
  `src/patch_beyond/simulation/clock.py`,
  `src/patch_beyond/simulation/engine.py` y
  `src/patch_beyond/communications/link.py`.
- **Cliente Godot:** `client/godot/project.godot`, traducciones CSV, scripts y
  escenas de mundo, jugador, estaciones y paneles de interfaz.
- **Pruebas:** `tests/integration/test_local_api.py` y pruebas de avance,
  escala y pausa en `tests/unit/simulation/test_engine.py`.
- **Documentos y operación:** `.gitignore`, `scripts/launch-phase-b.sh`,
  `README.md`, `CHANGELOG.md`, SAD, arquitectura Godot, ADR, contrato API,
  VVP, RTM, guía de integración, riesgos y este informe.

## 6. Resultados reales de pruebas

La línea base de Fase A se ejecutó antes de cambiar código: **74 pruebas
aprobadas**; Ruff format/lint y mypy pasaron; el CLI respondió a 2.25 s.

Verificación final de Fase B con Python 3.13.2:

| Control | Resultado |
|---|---|
| `python -m pytest -q` | **84 aprobadas en 4.53 s**. Incluye regresión Phase A, avance del reloj y API HTTP en loopback. |
| `python -m pip check` | Sin dependencias rotas. |
| `python -m ruff format --check src tests` | 44 archivos ya formateados. |
| `python -m ruff check src tests` | Todos los controles pasan. |
| `python -m mypy src` | Sin errores en 31 archivos fuente. |
| `python -m patch_beyond` | Completado: ida 1.0 s, retorno 2.25 s, tres eventos. |
| `python -m patch_beyond --json` | JSON válido; eventos en 1.0, 1.25 y 2.25 s; telemetría `Simulated`. |
| API loopback | Health, token, validación, orden, idempotencia concurrente, pausa, escala, paso, telemetría e historial aprobados. |
| Godot headless / interfaz gráfica | **Pendiente**: el ejecutable no está disponible. No se afirma carga ni revisión visual. |

Los tests que crean sockets locales se ejecutaron con permiso para conectar a
`127.0.0.1`. No se hizo captura del tráfico del sistema operativo.

## 7. Trazabilidad de requisitos

La matriz Phase B está en `docs/verification/RTM.md`. RF-001, RF-003, RF-019,
RNF-002 y RNF-004 tienen soporte funcional y evidencia Python/API dentro del
modelo genérico. RF-002, RF-004, RF-010, RF-017, RF-018, RF-034, RF-036,
RF-038, RF-043, RNF-006, RNF-010 y RNF-015 permanecen parciales por límites
de alcance, persistencia, accesibilidad o falta de ejecución de Godot. Ninguna
fila afirma conformidad total con ERS-001.

## 8. Instrucciones de lanzamiento

Desde la raíz, instala el proyecto en un entorno Python 3.13 y ejecuta el
servicio:

```bash
python -m pip install -e ".[dev]"
python -m patch_beyond.api --port 8765
```

En otra terminal con Godot 4 disponible:

```bash
godot --path client/godot
```

O desde Git Bash, abre ambos procesos con `bash scripts/launch-phase-b.sh`.
`GODOT_BIN` permite indicar la ruta del ejecutable y
`PATCH_BEYOND_API_PORT` configura el puerto. El servicio solo escucha en
`127.0.0.1`.

## 9. Defectos y limitaciones conocidos

- No se pudo abrir ni ejecutar el proyecto Godot. Puede haber errores de
  importación, sintaxis GDScript o distribución visual que solo se descubran
  al usar el motor.
- La interacción entre UI Godot y API está escrita, pero su ciclo completo no
  se verificó desde la aplicación.
- El servicio conserva una sesión en memoria por proceso; no guarda ni
  restaura sesiones y no admite varias sesiones aisladas a la vez.
- La primera ruta de reset es un bootstrap local; el token no protege frente
  a otro proceso malicioso que se ejecute con el mismo usuario.
- No se hizo auditoría formal ni monitoreo de tráfico del sistema operativo.
- El modelo usa distancia fija y vacío ideal. No representa Voyager real ni
  reconstruye el FDS histórico.
- La ERS-001 y sus criterios completos siguen pendientes.

## 10. Lista de verificación manual

Con Godot 4 instalado, completar esta lista de verificación manual:

- Abrir/importar `client/godot` en modo headless y en el editor.
- Observar la sala, los límites de colisión y el placeholder provisional.
- Mover en cuatro direcciones y diagonales; verificar la rapidez diagonal y
  usar E junto a las estaciones.
- Conectar, pausar, reanudar, cambiar escala y ejecutar eventos individuales.
- Mandar `get_state` y `request_telemetry`; validar ciclo y tiempos de Python.
- Confirmar unidades, hora, fuente, origen y procedencia de cada medición.
- Detener el API durante una lectura y una escritura; comprobar timeout,
  reintento de lectura y ausencia de reenvío de escrituras.
- Verificar teclado, foco, inglés, contraste, escala de texto y accesibilidad.

## 11. Preparación para Fase C

Obtener la ERS-001 autorizada y las fuentes primarias pertinentes. Definir un
adaptador de misión separado del motor genérico, procedencia con citas por
campo y reglas para datos desconocidos. Investigar el evento FDS de 2023–2024
con fuentes verificadas y separar hechos documentados de valores calculados,
estimados o simulados. Aprobar el diseño final de Patchesse y revisar riesgos,
trazabilidad, persistencia y tiempo antes de ampliar el entorno.

## Addendum — 4 de diciembre de 2026: estabilización Godot

La información anterior describe el estado al cerrar la integración inicial.
Este addendum la reemplaza para la disponibilidad y verificación actual de
Godot. Se encontró Godot 4.7.2 en `C:\Tools\Godot\` y se añadieron el
controlador/gestor de entradas, pantallas de menú y controles, HUD reorganizado,
terminal basada en catálogo Python, matriz funcional y pruebas live-scene.

Verificaciones actuales:

- Python: 85 pruebas aprobadas; Ruff format/lint, mypy, `pip check` y CLI
  pasan. El demo mantiene ida de 1.0 s y round trip de 2.25 s.
- Godot: importación y arranque de escena headless completados; las pruebas
  `movement_smoke_test.gd` y `phase_b_functional_test.gd` pasan contra procesos
  Python nuevos en loopback.
- Ventana gráfica: HUD, estado live, menú y misión observados en 960×640.
  Movimiento continuo con hardware, resoluciones adicionales, errores de API y
  accesibilidad permanecen en la lista manual.
- ERS-001 v0.6 continúa ausente; no se reclama conformidad con criterios no
  disponibles. No se modificó el motor científico Phase A.

El informe actualizado, las causas raíz y los resultados detallados están en
[`phase-b-stabilization-report.md`](phase-b-stabilization-report.md). La
matriz de cada control está en
[`../verification/ui-functional-matrix.md`](../verification/ui-functional-matrix.md)
y la lista visual/manual en
[`../verification/manual-gameplay-checklist.md`](../verification/manual-gameplay-checklist.md).
