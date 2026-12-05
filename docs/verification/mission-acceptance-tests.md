# Aceptación de Mission 00

Mission 00 (`mission_00_establishing_contact`, versión 2) empieza con ocho
objetivos obligatorios. `required_completed / required_total` se deriva de IDs
únicos; el total no cambia durante la misión. La visita a NAV está registrada
como tarea opcional por separado.

El jugador inicia en MCC-01. La misión permanece `available` después de
conectar Python hasta que el jugador abra el briefing y elija **Start Mission**.
Una misión activa ofrece **Resume Mission**; reabrir MCC conserva el token de
sesión y el progreso. El contador no avanza dos veces por interacciones
repetidas.

`mission_progress_test.gd` comprueba el total y las IDs, duplicados, evidencia
fuera de orden, rechazo de comandos, respuestas de sesiones antiguas, tareas
opcionales, finalización, reinicio, cambio de misión y separación del progreso
del tutorial.

`guided_mission_test.gd` inicia en MCC, conecta con una API Python recién
iniciada y verifica que conectar no inicie la misión. Después elige Start
Mission, la reanuda sin duplicar la sesión, cruza la puerta COM y realiza el
recorrido integrado. Usa una petición real
`request_telemetry`, verifica sus eventos y el RTT de 2.25 s, rechaza una
interpretación incorrecta, abre NAV con su tarea opcional, revisa MCC y
comprueba que la misión continúa en `8/8` hasta el reinicio confirmado. En modo
gráfico guarda las capturas del recorrido; también verifica que el estado COM
quepa en una línea legible y que la procedencia TLM sea visible sin scroll.

La prueba también comprueba que la referencia de comandos se puede buscar sin
insertar texto en la terminal. `operations_notebook_test.gd` verifica categorías,
búsqueda, deduplicación, abrir, eliminar y persistencia ConfigFile. La prueba
funcional verifica que J abre/cierra el cuaderno y que el reloj científico y
la sesión Python no cambian por hacerlo.

Desde la raíz del repositorio, inicia un proceso Python nuevo en una terminal
para cada prueba integrada:

```powershell
.\.venv\Scripts\python.exe -m patch_beyond.api --port 18789
```

En otra terminal, ejecuta cada regresión usando una sesión nueva:

```powershell
& "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" --path ".\client\godot" --script "res://tests/guided_mission_test.gd" -- --capture-training
```

La opción `--capture-training` requiere la versión gráfica de Godot y no debe
combinarse con `--headless`. La prueba de progreso y la del cuaderno no
requieren API. La suite Python verifica aparte el modelo de eventos y sus cinco
escalas de reloj. El recorrido automatizado no sustituye la comprobación manual
con teclado y ratón físicos.
