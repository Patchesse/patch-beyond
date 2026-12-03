# Informe de ingeniería — Fase A

**Proyecto:** PATCH Beyond | **Versión:** `0.1.0.dev0` | **Fecha:** 3 de
diciembre de 2026 | **Rama:** `codex/phase-a-scientific-simulation-engine`

## 1. Resumen ejecutivo

Se implementó el motor científico local de la Fase A: conversiones SI,
propagación ideal de señales, reloj virtual, cola determinista de eventos,
estado genérico de nave, comandos virtuales validados, comunicación interna,
telemetría simulada y demostración por terminal. La ejecución completa es
determinista para las mismas entradas y no requiere conexión de red.

La Fase A está técnicamente implementada y verificada en el alcance indicado
por el prompt, pero no equivale a aprobar o cubrir íntegramente ERS-001 v0.6.
La ERS no se encontró en el repositorio y varias áreas permanecen parciales,
como se detalla en la matriz de trazabilidad y en este informe.

## 2. Estado inicial encontrado

- El repositorio local estaba en `main` y tenía cambios previos: A.1 y su
  documentación/pruebas estaban preparados en el índice de Git, y README.md
  tenía un cambio sin preparar. Se conservaron esos cambios; no se reinició ni
  se limpió el árbol.
- Se creó la rama local de trabajo indicada arriba. No se hizo commit, push ni
  merge.
- La línea base de A.1 fue de **14 pruebas aprobadas** con el entorno `.venv`.
  El Python global no tenía pytest; el entorno del proyecto sí.
- No se encontró `ERS-001_PATCH_Beyond_v0.6.docx`. Sí estaba disponible
  `docs/references/Links-sources.txt`, pero sus enlaces no se consultaron.
  La implementación usó los requisitos explícitos del prompt y registró esta
  limitación. `docs/requirements/SRS.md` es otro borrador propuesto y no se
  usó como reemplazo.
- El conector GitHub seleccionado devolvió 404 para
  `Patchesse/patch-beyond` y no mostró repositorios de esa cuenta. Se trabajó
  contra el clon local y no se publicó nada.

## 3. Arquitectura implementada

El CLI crea una estación terrestre virtual, un modelo genérico de nave,
servicios de comando y telemetría, el reloj y el motor. El enlace convierte el
comando en eventos: llegada a la nave, término del procesamiento y llegada de
la respuesta. Cada salto de señal usa el tiempo de luz de ida; el comando no
cambia el estado de la nave hasta su evento de procesamiento completo.

La cola ordena por instante virtual, prioridad entera y secuencia de
inserción. Los errores del manejador quedan en el registro del evento y el
motor sigue con los siguientes eventos. Un límite de 10,000 eventos por mismo
instante detiene ciclos sin avance temporal.

El estado y los comandos son abstractos. `get_state`, `request_telemetry` y
`transition_state` son comandos propios de PATCH Beyond. No ejecutan
instrucciones del sistema operativo ni envían datos a una nave. La telemetría
generada contiene solo el estado categórico de este modelo y se marca
`Simulated`.

## 4. Archivos principales creados o actualizados

- Motor: `src/patch_beyond/simulation/`, `communications/`, `commands/`,
  `spacecraft/state.py`, `telemetry/`, `cli.py` y `__main__.py`.
- Física: `communications/latency.py`; A.1 (`physics/constants.py` y
  `physics/units.py`) se conservó.
- Pruebas: suites unitarias para física, reloj, eventos, comandos, estado y
  telemetría; suites de integración para comunicación, aislamiento y
  reproducibilidad.
- Documentación: README, changelog, arquitectura, verificación, trazabilidad,
  riesgos, unidades, propagación, reloj, eventos, telemetría, hoja de ruta y
  contexto de la carpeta Voyager 1.

## 5. Decisiones técnicas

- **Tiempo interno:** enteros de nanosegundos para ordenar y sumar instantes
  sin acumulación binaria. Los segundos públicos se cuantizan con
  round-half-to-even; menos de 0.5 ns puede resultar en cero. El enlace redondea
  cada latencia y duración de procesamiento hacia arriba al nanosegundo para
  que la respuesta no pueda adelantarse por cuantización.
- **Pausa:** `advance_by()` ordinario y `run()`/`run_until()` no avanzan durante
  la pausa. `process_next_event()` permite un paso explícito de un evento y
  mantiene la pausa activa.
- **Eventos:** `heapq`, prioridad numérica menor primero y secuencia estable en
  empates. Los errores se registran, el evento se consume y el motor continúa.
- **Comandos:** registro explícito y validación de parámetros antes de ejecutar
  la acción. La transición de estado solo se realiza si está permitida.
- **Dependencias:** ninguna dependencia de terceros en tiempo de ejecución;
  no se añadieron paquetes.

## 6. Modelos físicos y supuestos

La velocidad de la luz usa el valor del proyecto `299792458 m/s`. Para una
distancia fija en el vacío, `OWLT = distance_m / c` y
`RTT = 2 * OWLT + processing_s`. Las entradas son SI y finitas, y las
duraciones/distancias no pueden ser negativas. No se modelan movimiento,
ruido, atenuación, relatividad ni protocolos reales. No se revisaron fuentes
NASA/JPL/NIST durante esta tarea, así que no se afirma una auditoría externa ni
validación histórica.

## 7. Resultados reales de verificación

Ejecuciones realizadas con Python 3.13.2 dentro del entorno `.venv`:

| Control | Resultado |
|---|---|
| Línea base `python -m pytest -v` | 14 aprobadas antes de implementar módulos pendientes. |
| Regresión final `python -m pytest -v` | **74 aprobadas**. |
| `python -m pip check` | Sin dependencias rotas. |
| `python -m ruff format --check src tests` | 39 archivos ya formateados. |
| `python -m ruff check src tests` | Todos los controles pasan. |
| `python -m mypy src` | Sin errores en 27 archivos fuente. |
| `python -m patch_beyond` | Completado: ida 1.0 s, retorno mínimo 2.25 s, 3 eventos. |
| `python -m patch_beyond --json` | Completado; salida JSON válida con tiempos, telemetría y registro de eventos. |
| Exportación `--json-output` | Probada por integración; el archivo creado se puede leer como JSON. |
| Reproducibilidad | Dos ejecuciones iguales producen estructuras y JSON iguales. |
| Aislamiento | Prueba AST pasa para imports de red/proceso y llamadas prohibidas directas. No es monitoreo del sistema operativo ni auditoría formal. |

El caso V-01 devuelve exactamente 1.0 s para 299792.458 km. Con 0.25 s de
procesamiento, la demostración devuelve la respuesta en `t = 2.25 s`.

## 8. Trazabilidad

La matriz completa está en `docs/verification/RTM.md`. RF-001, RF-002,
RF-003, RF-004, RF-019, RNF-002, RNF-004, RNF-007 y RNF-015 tienen soporte
implementado y pruebas dentro de los límites declarados. RF-009, RF-010,
RF-021, RNF-003, RNF-005 y RNF-008 permanecen parciales. RF-036 está
implementado para el escenario local, con comprobación de aislamiento
estática. RNF-006 también tiene verificación parcial porque un control AST no
demuestra ausencia de todas las rutas indirectas o futuras. RNF-018 sigue
parcial: no se incorporaron componentes externos, pero tampoco se completó
una evaluación formal.

V-01, V-02 y V-07 se verificaron. V-03, V-05, V-08 y V-09 permanecen
parciales por persistencia, revisión de fuentes y límites de las pruebas de
aislamiento, conforme a `docs/verification/VVP.md`.

## 9. Demostración desde terminal

```bash
python -m patch_beyond --distance-km 299792.458 --processing-seconds 0.25
```

La salida muestra distancia, tiempo de propagación, procesamiento de un
comando de telemetría, una medición `Simulated`, tiempo de recepción y total de
eventos. Para exportar JSON:

```bash
python -m patch_beyond --json
python -m patch_beyond --json-output phase-a-result.json
```

## 10. Limitaciones científicas

- La ERS original y su criterio completo de procedencia no se pudieron revisar.
- El valor de luz y las fórmulas se heredaron del prompt/proyecto; no se hizo
  una consulta NIST independiente.
- El modelo de enlace usa distancia constante y vacío ideal.
- La nave no reproduce hardware, firmware, FDS ni datos históricos de Voyager
  1.
- Las mediciones son datos generados por software, no telemetría de misión.
- La pausa no incluye guardado/restauración del estado y la cola de eventos.
- No hay almacenamiento completo de sesiones ni de evidencia.

## 11. Riesgos pendientes

Ver el registro completo en `docs/safety/risk-register.md`. Los riesgos
principales son requisitos incompletos por ausencia de la ERS, simplificación
del modelo físico, interpretación errónea de la telemetría simulada,
ausencia de restauración de sesiones y alcance limitado del control estático
de aislamiento.

## 12. Estado final de Git y GitHub

La rama activa es `codex/phase-a-scientific-simulation-engine`. Los cambios
permanecen locales y sin commit; tampoco se hizo push o merge. Los cambios
previos del usuario se conservaron. El conector GitHub no dio acceso al
repositorio solicitado, por lo que no se pudo inspeccionar ni actualizar la
copia alojada desde el plugin.

## 13. Comandos para reproducir

Desde la raíz del repositorio, con el entorno `.venv` activo:

```bash
python -m pip check
python -m ruff format --check src tests
python -m ruff check src tests
python -m mypy src
python -m pytest -v
python -m patch_beyond
python -m patch_beyond --json
```

## 14. Preparación para Fase B

Antes de comenzar Fase B, obtener la ERS-001 v0.6 autorizada y resolver sus
requisitos abiertos; aprobar formalmente las decisiones de resolución y
pausa; definir el formato versionado de sesiones y sus pruebas de guardar y
restaurar; acordar el contrato de aplicación compartido por futuras
interfaces; y revisar el registro de riesgos. Mantener la separación entre
interfaz y motor. La reconstrucción de Voyager/FDS requiere evidencia y
validación específicas y pertenece a la Fase C según el alcance proporcionado.
